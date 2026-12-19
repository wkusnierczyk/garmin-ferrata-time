using Toybox.Application;
using Toybox.Communications;
using Toybox.System;
using Toybox.Timer;
using Toybox.WatchUi;

import Toybox.Lang;

class App extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    // The routes on the watch, from resources/routes/ (tools/route.py writes and checks them), and the
    // last one used, which the app opens on (Routes, #141).
    var routes as Array<RouteEntry> = [] as Array<RouteEntry>;
    var last as Number = 0;
    // The last one used, read, until the view has it: then only the feed holds it, so a route picked
    // later is the only one read.
    var route as Route?;
    var view as View?;
    // The climb kept for a resume (#54), not stale, its route on the watch: offered at the first view.
    var kept as Dictionary? = null;

    // The pages count from the ferrata head: the approach is a part of its own, shown only while on it
    // (its screen first, then the pages, #121).
    function onStart(state as Dictionary?) as Void {
        Log.say("app", "start");
        Widgets.loadGradeScale();
        Numbers.loadShowZero();
        Flow.loadAutoPause();
        Sounds.load();
        PageSet.load();
        routes = Routes.load();
        last = Routes.last(routes);
        keptClimb();
        var r = routes.size() > 0 ? Routes.open(routes[last]) : null;
        route = r;
        if (r != null) { Climb.use(r, :ferrata); }
        phone();
    }

    // The phone app (#80): its hello and bye say whether it listens (Phone.take), and in Premium its list
    // of the pages on comes as a message (PageSet.fromPhone, #125), and its battery for pages 26 and 27
    // (Phone.takeBattery, #81), any waiting delivered at once (take). The watch's hello tells it the app is open,
    // so it can send what changed: said at the start, then once a minute while the phone is connected
    // and its app does not listen (Phone.due), on one timer for as long as the app runs, in case its
    // Listen is tapped later or after a bye. No phone app, or no phone, is the usual case: the hello's
    // failure is silent.
    var helloTimer as Timer.Timer?;

    function phone() as Void {
        Phone.reset();
        voiceReset();
        Communications.registerForPhoneAppMessages(method(:onPhone));
        startHello();
    }

    // The hello and its timer: not in the unit tests' build (test.jungle), whose runner starts the app
    // around every test; there the twins below do nothing (the hello hung the simulator in CI).
    (:phone)
    function startHello() as Void {
        hello();
        var t = new Timer.Timer();
        t.start(method(:helloAgain), Phone.RESEND_MS, true);
        helloTimer = t;
    }

    (:phone)
    function hello() as Void {
        Communications.transmit({"t" => "hello", "v" => 1}, null, new Hello());
    }

    // The watch's bye, as Ferrata stops (onStop): the phone app stops sending it its battery (#81).
    // Best effort: the app may be gone before it is carried; the phone app also sends only in answer
    // to a hello or while it listens.
    (:phone)
    function bye() as Void {
        Communications.transmit({"t" => "bye", "v" => 1}, null, new Hello());
    }

    (:nophone)
    function startHello() as Void {
    }

    (:nophone)
    function hello() as Void {
    }

    (:nophone)
    function bye() as Void {
    }

    function helloAgain() as Void {
        if (Phone.due(System.getDeviceSettings().phoneConnected, System.getTimer())) { hello(); }
    }

    function stopHello() as Void {
        var t = helloTimer;
        if (t != null) { t.stop(); }
        helloTimer = null;
    }

    function onPhone(msg as Communications.PhoneAppMessage) as Void { take(msg.data); }

    // A message from the phone app. Both editions take its hello and bye (Phone.take): Lite talks to the
    // phone one way (#255, #295), the watch sending its hello and its cues (Sounds.send), and takes
    // nothing else, so the phone can't change what it does (with #224, routes too). It asks for no
    // spoken cues either (Say what's ahead is Premium's: Phone.ahead stays false). Premium takes the
    // rest (takePremium). By Edition.isPremium, so the development build's switch reaches it (#311).
    function take(data as Object?) as Void {
        premiumHello(data);
        if (Phone.take(data)) {
            if (!Edition.isPremium()) { Phone.ahead = false; }
            Log.say("app", Phone.listening ? "phone listens" : "phone bye");
            return;
        }
        takePremium(data);
    }

    // Premium's from the phone (#295: none of it in Lite): page 34's partner's values (#82,
    // Partner.take), its battery for pages 26 and 27 (#81), voice mode's messages (#232) and the list of
    // pages on (#125, #235).
    (:premium)
    function takePremium(data as Object?) as Void {
        if (!Edition.isPremium()) { return; }
        if (Partner.take(data, System.getTimer())) {
            WatchUi.requestUpdate();
            return;
        }
        if (Phone.takeBattery(data, System.getTimer())) {
            WatchUi.requestUpdate();
            return;
        }
        if (takeVoice(data)) {
            WatchUi.requestUpdate();
            return;
        }
        if (!PageSet.fromPhone(data)) { return; }
        Log.say("app", "pages " + PageSet.order());
        var v = view;
        if (v != null) { v.pagesChanged(); }
    }

    (:lite)
    function takePremium(data as Object?) as Void {}

    // The phone app's hello, as Premium reads it before Phone.take does: whether it offers Speak (voice
    // mode, #232, Ask.hello) and whether a partner is linked (page 34, #82, Partner.hello). Voice mode's
    // listening, what it heard and the question come to the flow (FlowMenus.takeVoice). Lite takes none
    // of it: none of voice mode or the partner is in Lite.
    (:premium)
    function premiumHello(data as Object?) as Void {
        if (!Edition.isPremium()) { return; }
        Ask.hello(data);
        Partner.hello(data);
    }

    (:premium)
    function takeVoice(data as Object?) as Boolean {
        var v = view, fl = v != null ? v.flow : null;
        return fl != null && fl.takeVoice(data);
    }

    (:premium)
    function voiceReset() as Void { Ask.reset(); }

    (:lite)
    function voiceReset() as Void {}

    (:lite)
    function premiumHello(data as Object?) as Void {}

    // A climb kept from the last run (#54): the app opens on its route, to ask RESUME CLIMB?. One
    // stale, or on a route no longer on the watch, is dropped without a word.
    (:noreplay, :nodemo)
    function keptClimb() as Void {
        var x = Resume.read();
        if (x == null) {
            Log.say("res", "none kept");
            return;
        }
        var i = Resume.offered(x, routes, Resume.now(), Resume.today());
        if (i < 0) {
            Log.say("res", "dropped " + (Resume.check(x, Resume.now(), Resume.today()) == null ? "stale or format" : "route gone"));
            Resume.write(null);
            return;
        }
        Log.say("res", "kept, route " + i);
        last = i;
        kept = x as Dictionary;
    }

    // Ferrata Demo and a replay build record nothing, so neither offers nor drops the climb the app
    // kept (review of #185): the replay build shares its storage.
    (:demo)
    function keptClimb() as Void {
    }

    (:replay)
    function keptClimb() as Void {
    }

    // A setting changed on the phone: the grade scale (#58), page 20's rows at 0:00 (#68), Auto Pause
    // (#208) and Sounds (#122), as their menus on the watch set them, and the pages on (#125), which
    // only the phone sets.
    function onSettingsChanged() as Void {
        Widgets.loadGradeScale();
        Numbers.loadShowZero();
        Flow.loadAutoPause();
        Sounds.load();
        PageSet.load();
        var v = view;
        if (v != null) { v.pagesChanged(); }
        // The settings menu, if open, shows the new values (#320).
        SettingsMenu.refresh();
        WatchUi.requestUpdate();
    }

    // A climb not saved is kept and its activity saved (#54); the GPS let go.
    function onStop(state as Dictionary?) as Void {
        stopHello();
        bye();
        var v = view;
        if (v != null) {
            var f = v.feed;
            if (f != null) {
                var r = f.recorder;
                Log.say("app", "stop phase " + f.tracker.phase + " running " + r.timing());
            }
            v.stop();
        } else {
            Log.say("app", "stop");
        }
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        var r = route;
        var v = new View(routes, last, r != null ? new AppFeed(r) : null);
        var fl = v.flow, d = kept;
        if (fl != null && d != null) { fl.offerResume(d); }
        kept = null;
        route = null;
        view = v;
        return [v, new Delegate(v)];
    }

}

// The outcome of a message to the phone app, the hello (App.phone), the bye or a cue (Sounds.send):
// nothing to do either way.
class Hello extends Communications.ConnectionListener {

    function initialize() {
        ConnectionListener.initialize();
    }

    function onComplete() as Void {
    }

    function onError() as Void {
    }
}
