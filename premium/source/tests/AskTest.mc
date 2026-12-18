using Toybox.Communications;

import Toybox.Lang;
import Toybox.Test;

// A flow that keeps voice mode's messages rather than sending them, with the phone connected or not.
class VoiceFlow extends UnitsFlow {

    var sent as Array<Dictionary> = [] as Array<Dictionary>;
    var connected as Boolean = true;

    function initialize() {
        UnitsFlow.initialize(new FlowFeed(RouteTest.demo()), false);
    }

    function sendVoice(c as Dictionary<Communications.TransmitKeyType, Communications.TransmitType>) as Void { sent.add(c); }

    function phoneConnected() as Boolean { return connected; }

    // The type of the last message sent, or "" with none.
    function last() as String {
        return sent.size() > 0 ? sent[sent.size() - 1]["t"] as String : "";
    }
}

// Voice mode on the watch (#232, Ask; the mock-up mocks/voice-mode, the owner's picks 232.1 A, 232.2 A,
// 232.7 A, 232.8 A): holding Up opens the Ask list over the climb, Speak first while the phone app
// offers it, then the questions; a row answers at once; Speak shows LISTENING until the phone's
// question comes, which the watch answers, or an error says why. Premium's.
module AskTest {

    // Test.assertEqualMessage for a value that may be null.
    function eq(actual as Object?, want as Object, msg as String) as Void {
        Test.assertMessage(actual != null && actual.equals(want), msg + ": " + actual + ", not " + want);
    }


    function hello(ask as Boolean) as Void {
        var h = {"t" => "hello", "v" => 1} as Dictionary<String, Object>;
        if (ask) { h["ask"] = true; }
        Ask.hello(h);
        Phone.take(h);
    }

    function done() as Void {
        Ask.reset();
        Phone.reset();
    }

    // A reply from the phone app to the request id (Codex on PR #306: every reply echoes it).
    function re(m as Dictionary<String, Object>, id as Object?) as Dictionary<String, Object> {
        if (id != null) { m["id"] = id; }
        return m;
    }

    // The id of the last listen the flow sent.
    function lastId(f as VoiceFlow) as Object? {
        for (var i = f.sent.size() - 1; i >= 0; i--) {
            if ("listen".equals(f.sent[i]["t"] as Object?)) { return f.sent[i]["id"] as Object?; }
        }
        return null;
    }

    // The phone app's hello says whether it offers Speak (its Ask by voice switch, 232.7 A); its bye
    // takes it back; another version, or anything else, changes nothing.
    (:test)
    function theHelloOffersSpeak(logger as Logger) as Boolean {
        Ask.reset();
        Test.assertMessage(!Ask.offered, "not at first");
        Ask.hello({"t" => "hello", "v" => 1, "ask" => true});
        Test.assertMessage(Ask.offered, "offered");
        Ask.hello({"t" => "hello", "v" => 2});
        Test.assertMessage(Ask.offered, "another version ignored");
        Ask.hello({"t" => "pages", "v" => 1});
        Test.assertMessage(Ask.offered, "another message ignored");
        Ask.hello({"t" => "hello", "v" => 1});
        Test.assertMessage(!Ask.offered, "a hello without it");
        Ask.hello({"t" => "hello", "v" => 1, "ask" => true});
        Ask.hello({"t" => "bye", "v" => 1});
        Test.assertMessage(!Ask.offered, "the bye");
        Ask.hello(null);
        done();
        return true;
    }

    // Speak: LISTENING and the listen to send; the phone's microphone, then what it heard (HEARD), then
    // the question, which the watch answers. NO PHONE with the phone not connected. Messages of
    // another kind are not voice's; one that comes while nothing waits is dropped.
    (:test)
    function listeningThenTheQuestion(logger as Logger) as Boolean {
        Ask.reset();
        Test.assertMessage(Ask.speak(false) == null, "nothing to send without a phone");
        eq(Ask.state, Ask.ERROR, "an error");
        eq(Ask.title, "NO PHONE", "NO PHONE");
        eq(Ask.take({"t" => "ask", "v" => 1, "q" => "exit"}), "", "a question nothing waits for: dropped");
        var c = Ask.speak(true) as Dictionary;
        eq(c["t"] as Object?, "listen", "the listen");
        var id = c["id"] as Object?;
        eq(Ask.state, Ask.LISTENING, "listening");
        Test.assertMessage(Ask.take({"t" => "pages", "v" => 1, "list" => []}) == null, "not voice's");
        Test.assertMessage(Ask.take(re({"t" => "ask", "v" => 2, "q" => "exit"}, id)) == null, "another version");
        eq(Ask.take(re({"t" => "listening", "v" => 1, "mic" => "headset"}, id)), "", "taken");
        eq(Ask.mic, "HEADSET", "the headset's microphone");
        eq(Ask.take(re({"t" => "heard", "v" => 1, "ok" => true, "text" => "how far to the exit"}, id)), "", "heard");
        eq(Ask.state, Ask.HEARD, "HEARD");
        eq(Ask.text, "'how far to the exit'", "the words, quoted");
        eq(Ask.take(re({"t" => "ask", "v" => 1, "q" => "rain"}, id)), "", "a question not known: taken, not answered");
        eq(Ask.take(re({"t" => "ask", "v" => 1, "q" => "exit"}, id)), "exit", "the question to answer");
        eq(Ask.take(re({"t" => "ask", "v" => 1, "q" => "aheadOff"}, id)), "aheadOff", "a command to show");
        Ask.show(["EXIT", "In 120 metres."], true);
        eq(Ask.state, Ask.ANSWER, "the answer");
        Test.assertMessage(Ask.spoken, "said by the phone too");
        done();
        return true;
    }

    // 232.8 A: the phone's reasons, each its error; NOTHING HEARD when the phone says nothing for the
    // ring's time and the grace after it, NOT UNDERSTOOD when no question follows HEARD. The answer
    // goes after its 8 s; an error stays until a key (the mock-up's).
    (:test)
    function whyItCannotAnswer(logger as Logger) as Boolean {
        var whys = ["nothing", "nomatch", "pack", "off", "phone", "junk"] as Array<String>;
        var titles = ["NOTHING HEARD", "NOT UNDERSTOOD", "NO OFFLINE SPEECH", "ASK BY VOICE OFF", "NOTHING HEARD", "NOTHING HEARD"] as Array<String>;
        for (var i = 0; i < whys.size(); i++) {
            Ask.reset();
            var c = Ask.speak(true) as Dictionary;
            Ask.take(re({"t" => "heard", "v" => 1, "ok" => false, "why" => whys[i]}, c["id"] as Object?));
            eq(Ask.state, Ask.ERROR, whys[i] + ": an error");
            eq(Ask.title, titles[i], whys[i]);
            eq((Ask.lines as Array<String>).size(), 2, "two lines");
        }
        Ask.reset();
        Ask.speak(true);
        Ask.tick(Ask.LISTEN_MS / 2);
        Test.assertMessage((Ask.left() - 0.5).abs() < 0.01, "the ring half gone");
        Ask.tick(Ask.LISTEN_MS / 2);
        eq(Ask.state, Ask.LISTENING, "still listening as the ring runs out");
        eq(Ask.left(), 0.0, "the ring gone");
        Ask.tick(Ask.GRACE_MS);
        eq(Ask.title, "NOTHING HEARD", "nothing came");
        Ask.tick(60000);
        eq(Ask.state, Ask.ERROR, "an error stays");
        var h = Ask.speak(true) as Dictionary;
        Ask.take(re({"t" => "heard", "v" => 1, "ok" => true, "text" => "hm"}, h["id"] as Object?));
        Ask.tick(Ask.HEARD_MS);
        eq(Ask.title, "NOT UNDERSTOOD", "no question followed");
        Ask.show(["NEXT", "In 40 metres."], false);
        Ask.tick(Ask.ANSWER_MS - 1);
        eq(Ask.state, Ask.ANSWER, "the answer shows its time");
        Ask.tick(1);
        eq(Ask.state, Ask.IDLE, "then goes");
        var sp = Ask.speak(true) as Dictionary;
        Ask.notSent(sp["id"] as Number);
        eq(Ask.title, "NO PHONE", "the listen not sent");
        done();
        return true;
    }

    // The keys: while the phone listens, only Back, which cancels; any key closes an answer or an error.
    (:test)
    function theKeys(logger as Logger) as Boolean {
        Ask.reset();
        Test.assertMessage(!Ask.press(:start), "nothing up: not taken");
        Ask.speak(true);
        Test.assertMessage(Ask.press(:up) && Ask.press(:start) && Ask.press(:down), "taken");
        Test.assertMessage(Ask.state == Ask.LISTENING && !Ask.cancelled, "still listening");
        Test.assertMessage(Ask.press(:back) && Ask.cancelled, "Back cancels");
        eq(Ask.state, Ask.IDLE, "closed");
        Ask.show(["NEXT", "x"], false);
        Test.assertMessage(Ask.press(:start) && !Ask.cancelled && !Ask.up(), "Start closes the answer");
        Ask.fail("nomatch");
        Test.assertMessage(Ask.press(:up) && !Ask.up(), "Up closes the error");
        done();
        return true;
    }

    // 232.1 A: holding Up opens the Ask list while the climb goes on (not before the start), over
    // the pages, the climb not paused; the questions as rows, Speak first only while the phone app
    // listens and offers it. A row answers at once, on the watch, and to the phone app while it listens.
    (:test)
    function theAskList(logger as Logger) as Boolean {
        done();
        var f = new VoiceFlow();
        Test.assertMessage(f.openAsk(), "before the start too (#311)");
        var m = f.menu as FlowMenu;
        eq(m.items[m.items.size() - 1].id, :about, "About last");
        for (var i = 0; i < m.items.size(); i++) {
            Test.assertMessage(m.items[i].id != :askRow && m.items[i].id != :speak, "no question before the climb: " + FlowTest.ids(m));
        }
        f.press(:back);
        Test.assertMessage(f.menu == null, "Back closes it");
        f.feed.start(:head);
        Test.assertMessage(f.openAsk(), "during the climb");
        m = f.menu as FlowMenu;
        eq(m.id, :ask, "the Ask list");
        Test.assertMessage(FlowTest.ids(m).find("Next, Exit, Time left, Grade, Where, Last ride, Battery, ") == 0,
            "no Speak: the phone app does not offer it: " + FlowTest.ids(m));
        eq(m.items[m.items.size() - 1].id, :about, "About last");
        Test.assertMessage(!f.feed.paused(), "the climb goes on");
        Test.assertMessage(!m.items[0].premium, "nothing tagged in Premium");
        f.press(:start);
        Test.assertMessage(f.menu == null, "the list closes");
        eq(Ask.state, Ask.ANSWER, "the answer shows");
        eq(Ask.title, "NEXT", "to Next");
        Test.assertMessage(!Ask.spoken && f.sent.size() == 0, "no phone app listening: nothing sent");
        Test.assertMessage(f.onScreen(), "over the pages");
        Test.assertMessage(f.press(:down) && !Ask.up() && !f.onScreen(), "a key closes it, back to the pages");
        hello(false);
        Test.assertMessage(f.openAsk(), "again");
        eq((f.menu as FlowMenu).items[0].id, :askRow, "no Speak while not offered");
        f.press(:down);
        f.press(:start);
        eq(Ask.title, "EXIT", "Exit");
        eq(f.last(), "answer", "the answer to the phone app, which listens");
        eq(f.sent[0]["q"] as Object?, "exit", "to exit");
        eq(f.sent[0]["row"] as Object?, true, "asked by a row");
        Test.assertMessage(Ask.spoken, "said by the phone too");
        Test.assertMessage(f.openAsk(), "over an answer, the list again");
        Test.assertMessage(!Ask.up(), "the answer gone");
        f.press(:back);
        hello(true);
        f.openAsk();
        m = f.menu as FlowMenu;
        eq(m.items[0].id, :speak, "Speak first, offered");
        eq(m.items[0].colour, Flow.VOICE, "in the voice's orange");
        eq(m.items[7].label, "Battery", "then the questions");
        eq(m.items[m.items.size() - 1].label, "About", "then About");
        f.feed.discard();
        done();
        return true;
    }

    // Speak: LISTENING over the pages, the listen sent; the phone's question answered, its answer sent;
    // Back while listening cancels it; NO PHONE with the phone not connected; anything of the flow
    // opening over it (a prompt) closes it.
    (:test)
    function speakAndTheAnswer(logger as Logger) as Boolean {
        done();
        var f = new VoiceFlow();
        f.feed.start(:head);
        hello(true);
        f.openAsk();
        f.press(:start);
        eq(Ask.state, Ask.LISTENING, "listening");
        eq(f.last(), "listen", "the listen sent");
        Test.assertMessage(f.onScreen(), "over the pages");
        Test.assertMessage(!f.openAsk(), "holding Up while it listens: nothing");
        f.press(:down);
        eq(Ask.state, Ask.LISTENING, "Down does nothing");
        var id = lastId(f);
        Test.assertMessage(f.takeVoice(re({"t" => "heard", "v" => 1, "ok" => true, "text" => "what's next"}, id)), "heard");
        Test.assertMessage(f.takeVoice(re({"t" => "ask", "v" => 1, "q" => "time"}, id)), "the question");
        eq(Ask.title, "TIME LEFT", "answered");
        eq(f.last(), "answer", "its figures to the phone app");
        Test.assertMessage((f.sent[f.sent.size() - 1]["row"] as Object?) == null, "asked by voice");
        eq(f.sent[f.sent.size() - 1]["id"] as Object?, id as Object, "the answer carries the request's id");
        Test.assertMessage(!f.takeVoice({"t" => "battery", "v" => 1}), "not voice's");
        f.press(:start);
        f.openAsk();
        f.press(:start);
        var n = f.sent.size();
        f.takeVoice(re({"t" => "ask", "v" => 1, "q" => "aheadOn"}, lastId(f)));
        eq(Ask.text, "Say what's ahead: on.", "the phone's command shown");
        eq(f.sent.size(), n, "and nothing sent back");
        f.press(:start);
        f.openAsk();
        f.press(:start);
        f.press(:back);
        eq(f.last(), "cancel", "Back cancels");
        Test.assertMessage(!Ask.up() && f.feed.running(), "back to the pages, the climb going");
        f.connected = false;
        f.openAsk();
        n = f.sent.size();
        f.press(:start);
        eq(Ask.title, "NO PHONE", "NO PHONE");
        eq(f.sent.size(), n, "nothing sent");
        f.press(:start);
        f.connected = true;
        f.openAsk();
        f.press(:start);
        f.open(f.pauseMenu(), null);
        f.tick(1000);
        Test.assertMessage(!Ask.up(), "a menu over it closes it");
        eq(f.last(), "cancel", "cancelling the listening");
        f.feed.discard();
        done();
        return true;
    }

    // Every request has an id, and only replies that echo the active one count (Codex on PR #306): a
    // late ask or heard from a question cancelled, or one before it, never lands in the next; a reply
    // with no id is dropped too. A row's answer carries an id of its own, which supersedes a listen.
    (:test)
    function repliesAreTiedToTheirRequest(logger as Logger) as Boolean {
        done();
        var first = Ask.speak(true) as Dictionary, a = first["id"] as Object?;
        Test.assertMessage(a instanceof Number, "the listen carries an id: " + a);
        Ask.press(:back);
        var second = Ask.speak(true) as Dictionary, b = second["id"] as Object?;
        Test.assertMessage(b instanceof Number && !b.equals(a), "a new id for the next listen: " + b);
        eq(Ask.take(re({"t" => "ask", "v" => 1, "q" => "exit"}, a)), "", "the cancelled question's late ask: dropped");
        eq(Ask.state, Ask.LISTENING, "still listening for the second");
        Ask.take(re({"t" => "heard", "v" => 1, "ok" => false, "why" => "nothing"}, a));
        eq(Ask.state, Ask.LISTENING, "the first's late error does not end the second");
        Ask.take({"t" => "heard", "v" => 1, "ok" => false, "why" => "nothing"});
        eq(Ask.state, Ask.LISTENING, "nor a reply with no id");
        eq(Ask.take(re({"t" => "ask", "v" => 1, "q" => "next"}, b)), "next", "the second's own ask");
        Ask.close();
        var f = new VoiceFlow();
        f.feed.start(:head);
        hello(false);
        Test.assertMessage(f.openAsk(), "the list");
        f.press(:start);
        var row = f.sent[f.sent.size() - 1], rid = row["id"] as Object?;
        eq(row["t"] as Object?, "answer", "a row's answer");
        Test.assertMessage(rid instanceof Number && !rid.equals(b), "with an id of its own: " + rid);
        f.feed.discard();
        done();
        return true;
    }

    // The review of PR #306: the watch tells the phone to stop when it gives up waiting (NOTHING HEARD,
    // NOT UNDERSTOOD), so a late command never runs; the ring starts again when the phone says it
    // listens; a failed send of an earlier request leaves the current one alone.
    (:test)
    function givingUpCancelsAndTheRingFollowsThePhone(logger as Logger) as Boolean {
        done();
        var f = new VoiceFlow();
        f.feed.start(:head);
        hello(true);
        f.openAsk();
        f.press(:start);
        var id = lastId(f);
        f.tick(5000);
        f.takeVoice(re({"t" => "listening", "v" => 1, "mic" => "phone"}, id));
        Test.assertMessage(Ask.left() > 0.99, "the ring full again once the phone listens: " + Ask.left());
        f.tick(Ask.LISTEN_MS + Ask.GRACE_MS);
        eq(Ask.title, "NOTHING HEARD", "nothing came");
        eq(f.last(), "cancel", "the phone told to stop");
        eq(f.sent[f.sent.size() - 1]["id"] as Object?, id as Object, "that request");
        f.press(:start);
        f.openAsk();
        f.press(:start);
        id = lastId(f);
        f.takeVoice(re({"t" => "heard", "v" => 1, "ok" => true, "text" => "hm"}, id));
        f.tick(Ask.HEARD_MS);
        eq(Ask.title, "NOT UNDERSTOOD", "no question came");
        eq(f.last(), "cancel", "the phone told to stop again");
        f.press(:start);
        var a = Ask.speak(true) as Dictionary;
        Ask.press(:back);
        Ask.speak(true);
        Ask.notSent(a["id"] as Number);
        eq(Ask.state, Ask.LISTENING, "an earlier request's failed send: ignored");
        f.feed.discard();
        done();
        return true;
    }

    // Holding Up over an answer on page 20 or 21 opens its GRADES, as without it (the review of PR #306).
    (:test)
    function holdingUpOverAnAnswerOnPageTwenty(logger as Logger) as Boolean {
        done();
        var f = new VoiceFlow();
        f.feed.start(:head);
        f.openAsk();
        f.press(:start);
        eq(Ask.state, Ask.ANSWER, "an answer");
        Test.assertMessage(f.openPageMenu(Pages.GRADES_PAGE), "GRADES over it");
        eq((f.menu as FlowMenu).id, :grades, "GRADES");
        Test.assertMessage(!Ask.up(), "the answer gone");
        f.feed.discard();
        done();
        return true;
    }

    // Pages 20 and 21's menu, GRADES, has an Ask row (owner, 2026-12-18): Start opens the Ask list,
    // Back returns to GRADES.
    (:test)
    function pagesTwentyAndTwentyOneAsk(logger as Logger) as Boolean {
        done();
        var f = new VoiceFlow();
        f.feed.start(:head);
        Test.assertMessage(f.openPageMenu(Pages.GRADES_PAGE), "GRADES");
        var g = f.menu as FlowMenu;
        eq(g.items[2].label, "Ask", "the Ask row, last");
        Test.assertMessage(!g.items[2].premium, "not tagged in Premium");
        f.press(:up);
        f.press(:start);
        eq((f.menu as FlowMenu).id, :ask, "the Ask list");
        f.press(:back);
        eq((f.menu as FlowMenu).id, :grades, "Back: GRADES");
        f.press(:back);
        f.feed.discard();
        done();
        return true;
    }
}
