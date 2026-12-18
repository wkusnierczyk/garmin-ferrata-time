import Toybox.Lang;
import Toybox.Test;

// Lite's resume after a crash or a restart (#54; #255, #295): Lite records nothing, but keeps the climb
// all the same, without the activity's counts, and offers it at the next launch. On PromptTest's route,
// as ResumeTest (Premium's, with the counts): the car park (1000 m) 1000 m before the head.
module ResumeLiteTest {

    function flow() as FlowMenus {
        return new UnitsFlow(new FixFeed(PromptTest.route()), false);
    }

    function input(f as FlowMenus) as FixInput {
        return (f.feed as FixFeed).set;
    }

    // On the approach from the car park, ten minutes on, the climb kept at its changes.
    function walked() as FlowMenus {
        var f = flow();
        input(f).alt = 1000.0;
        f.feed.start(:approachPoint);
        input(f).t += 600;
        input(f).alt = 1040.0;
        input(f).lat = 46.004;
        input(f).lon = 7.0;
        f.feed.tick();
        f.tick(1000);
        return f;
    }

    // Kept, offered at the next launch, restored paused where it was, and closed with nothing to save.
    (:test, :lite)
    function liteResumesWithoutRecording(logger as Logger) as Boolean {
        var f = walked();
        Test.assertMessage(!f.feed.records() && f.feed.recorder.toDict() == null, "nothing recorded");
        var d = f.feed.kept;
        Test.assertMessage(d != null, "the climb kept");
        var g = flow();
        input(g).t = input(f).t + 3600;
        g.offerResume(d as Dictionary);
        Test.assertMessage(g.menu != null && (g.menu as FlowMenu).id == :resume, "RESUME CLIMB? asks");
        g.press(:start);
        Test.assertMessage(g.menu == null && g.feed.paused(), "resumed, paused");
        Test.assertEqualMessage(g.feed.tracker.d, f.feed.tracker.d, "where it was");
        Test.assertMessage(g.feed.recorder.toDict() == null, "still nothing recorded");
        g.closing();
        Test.assertMessage(g.feed.kept != null, "kept again as the app closes");
        return true;
    }

    // A climb kept by a build that keeps Premium's too (the development build as Premium, then its switch
    // turned to Lite): the boundaries passed, the time in each grade, the battery's readings and the
    // activity's counts are kept beside the rest. Lite reads none of them and resumes the climb all the
    // same, where it was (#295).
    (:test, :lite)
    function liteResumesAClimbKeptWithPremiumsData(logger as Logger) as Boolean {
        var f = walked();
        var d = f.feed.kept as Dictionary;
        var t = d["t"] as Dictionary;
        t["bounds"] = [0, 120] as Array<Number>;
        t["grades"] = [0, 60, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] as Array<Number>;
        t["bt0"] = 0.0;
        t["bc0"] = 90.0;
        t["blo"] = 88.0;
        d["r"] = {"land" => 1, "alt" => 0, "pause" => 2, "other" => 0, "prompts" => 1, "taken" => 1,
            "promptedAt" => -1, "screen" => [0, 60], "calT" => 0, "part" => 1, "lap0" => 0.0, "due" => false};
        var g = flow();
        input(g).t = input(f).t + 3600;
        g.offerResume(d);
        Test.assertMessage(g.menu != null && (g.menu as FlowMenu).id == :resume, "RESUME CLIMB? asks");
        g.press(:start);
        Test.assertMessage(g.menu == null && g.feed.paused(), "resumed, paused");
        Test.assertEqualMessage(g.feed.tracker.d, f.feed.tracker.d, "where it was");
        return true;
    }

    // A climb kept on a route Lite only lists by name, tagged Premium (the development build's switch
    // turned to Lite after a climb on the Sulzfluh), is not on the watch for Lite: dropped, as one on a
    // route gone.
    (:test, :lite)
    function liteDropsAClimbOnAPremiumRoute(logger as Logger) as Boolean {
        var d = walked().kept() as Dictionary, list = Routes.load();
        Test.assertEqualMessage(Resume.offered(d, list, Resume.now(), Resume.today()), -1, "its route is not on the watch");
        d["route"] = "daubenhorn";
        Test.assertEqualMessage(Resume.offered(d, list, Resume.now(), Resume.today()), 0, "the Daubenhorn's is offered");
        d["route"] = "sulzfluh";
        Test.assertEqualMessage(Resume.offered(d, list, Resume.now(), Resume.today()), -1, "the Sulzfluh's is not");
        return true;
    }
}
