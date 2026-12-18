using Toybox.Math;
using Toybox.System;

import Toybox.Lang;
import Toybox.Test;

// Pages 16 to 19 (#67, design/page-16.md): progress as done and total, from the tracker's state, in
// the watch's units, laid out from the widest values so nothing moves, 6 % of the width clear of the
// edge at every size the app builds for.
module NumbersTest {

    // A route with an approach of len metres, up gained, and a short ferrata.
    function withApproach(len as Number, up as Number) as Route {
        return Route.fromJson({"format" => 1, "units" => "m", "id" => "a", "name" => "A", "short" => "A",
            "approach" => [{"len" => len, "up" => up, "grade" => 0, "min" => 180, "name" => "Walk", "side" => 0.0}],
            "sections" => [{"len" => 100, "up" => 100, "grade" => 3, "min" => 10, "name" => "Wall", "side" => 0.0}],
            "points" => [{"kind" => "approach", "at" => -len, "type" => "Car park", "name" => "Car park"},
                {"kind" => "head", "at" => 0, "alt" => 1000, "name" => "Head"},
                {"kind" => "top", "at" => 100, "name" => "Top"}]}) as Route;
    }

    // The parts the fit is checked on, [route, part]: the demo's ferrata, the Daubenhorn's (four-digit
    // path, three-digit ascent), and a long one whose path has four digits in metres and five in feet
    // (longFerrata). Ferratas only: on the approach pages 16 to 19 draw the ferrata (#90).
    function parts() as Array<Array> {
        return [[RouteTest.demo(), :ferrata], [PagesTest.daubenhorn(false), :ferrata], [longFerrata(), :ferrata]] as Array<Array>;
    }

    // A ferrata of eight 400 m sections climbing 50 m each: a path of 3225 m, 10581 ft, and 400 m up.
    function longFerrata() as Route {
        var sections = [] as Array<Dictionary>;
        for (var i = 0; i < 8; i++) {
            sections.add({"len" => 400, "up" => 50, "grade" => 1 + i % 5, "min" => 30, "name" => "S" + i, "side" => 0.0});
        }
        return Route.fromJson({"format" => 1, "units" => "m", "id" => "long", "name" => "Long", "short" => "Long",
            "sections" => sections, "points" => [{"kind" => "head", "at" => 0, "alt" => 1000, "name" => "Head"},
                {"kind" => "top", "at" => 3200, "name" => "Top"}]}) as Route;
    }

    // States along the part in use: the start, every section's end and middle, and the end; the active
    // time a quarter of the metres done, the pace 1, and at the end once more with an estimate past
    // ten hours (h:mm a digit wider).
    function states() as Array<Climb.State> {
        var out = [] as Array<Climb.State>;
        for (var i = 0; i <= Climb.count(); i++) {
            var b = Climb.dAt(i).toFloat();
            out.add(at(b, b / 4, 1.0));
            if (i < Climb.count()) { var m = (b + Climb.dAt(i + 1)) / 2; out.add(at(m, m / 4, 1.0)); }
        }
        out.add(at(Climb.totalD().toFloat(), 605.0, 1.0));
        return out;
    }

    // states() thinned, for the test that draws the climb through on every part (#217): every section's
    // boundary, the middle of every third section and of the last, and the top past ten hours.
    function sampled() as Array<Climb.State> {
        var all = states(), n = Climb.count(), out = [] as Array<Climb.State>;
        for (var i = 0; i < n; i++) {
            out.add(all[2 * i]);
            if (i % 3 == 0 || i == n - 1) { out.add(all[2 * i + 1]); }
        }
        out.add(all[2 * n]);
        out.add(all[2 * n + 1]);
        return out;
    }

    // The state at distance d, active minutes in at pace (the clock as the active time: no pause), the
    // active time set for the pages as the view sets it.
    function at(d as Float, active as Float, pace as Float) as Climb.State {
        Numbers.activeMin = active;
        return Climb.State.placed(d, Climb.heightAtDistance(d), active, pace, 480.0, 25);
    }

    // The state st as the view hands it to the pages: its active time set (the states here have no pause).
    function shown(st as Climb.State) as Climb.State {
        Numbers.activeMin = st.elapsed();
        return st;
    }

    function text(r as Array<String>) as String { return r[0] + " of " + r[1] + " " + r[2]; }

    // Pages 16 to 19 follow page 15 in the cycle, pages 16L to 19L after them (#202), page 20 after
    // those (GradesTest); the tap zone stays page 15's.
    (:test)
    function progressPagesFollowPageFifteen(logger as Logger) as Boolean {
        Test.assertEqualMessage(Pages.pageAt(Pages.SECTION_PAGE), 14, "page 15 at the tap zone's place");
        for (var k = 0; k < 4; k++) {
            Test.assertEqualMessage(Pages.pageAt(Pages.SECTION_PAGE + 1 + k), 15 + k, "page " + (16 + k) + " after page " + (15 + k));
            Test.assertEqualMessage(Pages.pageAt(Pages.LEFT_PAGE + k), Pages.LEFT + k, "page " + (16 + k) + "L at its place");
        }
        Test.assertEqualMessage(Pages.LEFT_PAGE, Pages.SECTION_PAGE + 5, "page 16L after page 19");
        Test.assertEqualMessage(Pages.pageAt(Pages.LEFT_PAGE + 4), 19, "page 20 after page 19L");
        Test.assertEqualMessage(Pages.GRADES_PAGE, Pages.LEFT_PAGE + 4, "page 20's place");
        // Every page in the cycle once, page 32P (#209) among them.
        var seen = [] as Array<Number>;
        for (var p = 0; p < Pages.COUNT; p++) {
            var page = Pages.pageAt(p);
            Test.assertMessage(seen.indexOf(page) < 0, "page " + (page + 1) + " twice");
            seen.add(page);
        }
        Test.assertMessage(seen.indexOf(Pages.PLAIN) >= 0, "page 32P in the cycle");
        return true;
    }

    // The rows on a wall 300 m across and 400 m up (a path of 500 m) of 10 guidebook minutes, halfway, 75
    // minutes in: 250 of 500 m, 200 of 400 m, and 1:15 of 1:20 at the guidebook's pace, of 1:25 at twice it.
    (:test)
    function rowsReadTheRoute(logger as Logger) as Boolean {
        Climb.use(RouteTest.made([[300, 400]] as Array<Array<Number> >), :ferrata);
        var st = at(150.0, 75.0, 1.0);
        Test.assertEqualMessage(text(Numbers.rowIn(st, 0, false)), "250 of 500 m", "distance");
        Test.assertEqualMessage(text(Numbers.rowIn(st, 1, false)), "200 of 400 m", "ascent");
        Test.assertEqualMessage(text(Numbers.rowIn(st, 2, false)), "1:15 of 1:20 ", "time");
        Test.assertEqualMessage(Numbers.rowIn(at(150.0, 75.0, 2.0), 2, false)[1], "1:25", "the estimate at twice the guidebook");
        Test.assertEqualMessage(Numbers.rowIn(at(0.0, 595.0, 1.0), 2, false)[1], "10:05", "an estimate past ten hours");
        Test.assertEqualMessage(Numbers.hmm(-3.0), "0:00", "never below 0");
        return true;
    }

    // In feet (the watch's elevation units, owner 2026-11-27): the same wall, 820 of 1640 ft along, 656
    // of 1312 ft up; the time as in metres. The page draws the watch's own units.
    (:test)
    function rowsInFeet(logger as Logger) as Boolean {
        Climb.use(RouteTest.made([[300, 400]] as Array<Array<Number> >), :ferrata);
        var st = at(150.0, 75.0, 1.0);
        Test.assertEqualMessage(text(Numbers.rowIn(st, 0, true)), "820 of 1640 ft", "distance");
        Test.assertEqualMessage(text(Numbers.rowIn(st, 1, true)), "656 of 1312 ft", "ascent");
        Test.assertEqualMessage(text(Numbers.rowIn(st, 2, true)), "1:15 of 1:20 ", "time");
        // Converted, not relabelled: a 100 m ascent is 328 ft, as Widgets converts (x 3.28084).
        Climb.use(RouteTest.made([[100, 100]] as Array<Array<Number> >), :ferrata);
        Test.assertEqualMessage(Numbers.rowIn(at(100.0, 10.0, 1.0), 1, true)[1], "328", "100 m up in feet");
        Test.assertEqualMessage(Numbers.rowIn(at(100.0, 10.0, 1.0), 1, false)[1], "100", "100 m up in metres");
        var ft = Widgets.feet();
        Test.assertEqualMessage(text(Numbers.row(st, 1)), text(Numbers.rowIn(st, 1, ft)), "the watch's units, feet " + ft);
        return true;
    }

    // Ascent counts height gained: up 50, down 20, up 30 gains 80; halfway down the descent 50 are
    // climbed, at the top 80. The path is the three slopes, 112 + 102 + 104 m.
    (:test)
    function ascentCountsHeightGained(logger as Logger) as Boolean {
        Climb.use(RouteTest.made([[100, 50], [100, -20], [100, 30]] as Array<Array<Number> >), :ferrata);
        Test.assertEqualMessage(text(Numbers.rowIn(at(150.0, 10.0, 1.0), 1, false)), "50 of 80 m", "halfway down");
        Test.assertEqualMessage(text(Numbers.rowIn(at(300.0, 10.0, 1.0), 1, false)), "80 of 80 m", "at the top");
        Test.assertEqualMessage(text(Numbers.rowIn(at(300.0, 10.0, 1.0), 0, false)), "318 of 318 m", "the path");
        return true;
    }

    // On an approach that gains no height its ascent is 0 of 0, not of 1 (#90: Climb.totalU's guard is gone).
    (:test)
    function flatApproachGainsNothing(logger as Logger) as Boolean {
        Climb.use(withApproach(200, 0), :approach);
        Test.assertEqualMessage(text(Numbers.rowIn(at(100.0, 10.0, 1.0), 1, false)), "0 of 0 m", "ascent");
        Test.assertEqualMessage(text(Numbers.rowIn(at(100.0, 10.0, 1.0), 0, false)), "100 of 200 m", "distance");
        return true;
    }

    // Driven by the tracker (TrackerTest.climbing): about 60 m up the demo's first wall in 12 minutes,
    // then an hour's pause. The stopwatch is active time (owner, 2026-11-27): pages 16 and 19 show 0:12
    // after the pause as before it, not the clock's 1:12; the distance and the ascent hold; the estimate
    // is the active time and the time left, both as before: the pace counts active time too (#195).
    (:test)
    function aPauseIsLeftOutOfTheTime(logger as Logger) as Boolean {
        var t = TrackerTest.climbing(60), before = t.state();
        Numbers.activeMin = t.activeS / 60.0;
        var b = [Numbers.rowIn(before, 0, false), Numbers.rowIn(before, 1, false), Numbers.rowIn(before, 2, false)] as Array<Array<String> >;
        Test.assertEqualMessage(b[2][0], "0:12", "12 minutes");
        t.pause(TrackerTest.at(12, 1350.0));
        t.update(TrackerTest.at(72, 1350.0));
        var after = t.state();
        Numbers.activeMin = t.activeS / 60.0;
        Test.assertEqualMessage(Numbers.hmm(after.elapsed()), "1:12", "the clock counts the pause");
        Test.assertEqualMessage(Numbers.rowIn(after, 2, false)[0], "0:12", "the stopwatch does not");
        Test.assertEqualMessage(Numbers.rowIn(after, 0, false)[0], b[0][0], "the distance holds");
        Test.assertEqualMessage(Numbers.rowIn(after, 1, false)[0], b[1][0], "the ascent holds");
        Test.assertEqualMessage(Numbers.rowIn(after, 2, false)[1], b[2][1], "the estimate holds");
        Test.assertEqualMessage(Numbers.rowIn(after, 2, false)[1], Numbers.hmm(12.0 + after.left()), "active and left");
        // Pages 16 and 19 draw it.
        var d = PagesTest.draw();
        Pages.drawPage(15, d, after);
        Pages.drawPage(18, d, after);
        return true;
    }

    // Pages 16L to 19L (#202): the wall of rowsReadTheRoute, halfway, 75 minutes in: 250 of 500 m, 200
    // of 400 m and 0:05 of 1:20 left; at the head the whole totals, at the top 0, 0 and 0:00.
    (:test)
    function leftRowsReadTheRoute(logger as Logger) as Boolean {
        Climb.use(RouteTest.made([[300, 400]] as Array<Array<Number> >), :ferrata);
        var st = at(150.0, 75.0, 1.0);
        Test.assertEqualMessage(text(Numbers.leftIn(st, 0, false)), "250 of 500 m", "distance");
        Test.assertEqualMessage(text(Numbers.leftIn(st, 1, false)), "200 of 400 m", "ascent");
        Test.assertEqualMessage(text(Numbers.leftIn(st, 2, false)), "0:05 of 1:20 ", "time");
        Test.assertEqualMessage(text(Numbers.leftIn(st, 0, true)), "820 of 1640 ft", "distance in feet");
        Test.assertEqualMessage(Numbers.leftIn(at(150.0, 75.0, 2.0), 2, false)[0], "0:10", "at twice the guidebook");
        Test.assertEqualMessage(text(Numbers.leftIn(at(0.0, 0.0, 1.0), 0, false)), "500 of 500 m", "the whole at the head");
        Test.assertEqualMessage(text(Numbers.leftIn(at(0.0, 0.0, 1.0), 2, false)), "0:10 of 0:10 ", "the whole time at the head");
        var top = at(300.0, 20.0, 1.0);
        for (var k = 0; k < 3; k++) {
            Test.assertEqualMessage(Numbers.leftIn(top, k, false)[0], k == 2 ? "0:00" : "0", "nothing left at the top, row " + k);
        }
        return true;
    }

    function minutes(s as String) as Number {
        var c = s.find(":") as Number;
        var h = (s.substring(0, c) as String).toNumber() as Number, m = (s.substring(c + 1, s.length()) as String).toNumber() as Number;
        return h * 60 + m;
    }

    // Left and done add up to the total as drawn (owner, 2026-12-01: each rounded as drawn), at every
    // place of every part, in metres and in feet, the estimate past ten hours too; the totals the DONE
    // pages', and the time left within a minute's rounding of page 31's (the time to the top).
    (:test)
    function leftAndDoneMakeTheTotal(logger as Logger) as Boolean {
        var ps = parts();
        for (var p = 0; p < ps.size(); p++) {
            Climb.use(ps[p][0] as Route, ps[p][1] as Symbol);
            var sts = states();
            for (var s = 0; s < sts.size(); s++) {
                var st = shown(sts[s]);
                for (var u = 0; u < 2; u++) {
                    for (var k = 0; k < 3; k++) {
                        var done = Numbers.rowIn(st, k, u == 1), left = Numbers.leftIn(st, k, u == 1);
                        var where = "part " + p + ", state " + s + ", row " + k + (u == 1 ? " in feet" : "") + ": " + left + " and " + done;
                        Test.assertEqualMessage(left[1], done[1], where + ": the same total");
                        Test.assertEqualMessage(left[2], done[2], where + ": the same unit");
                        var sum = k == 2 ? minutes(left[0]) + minutes(done[0]) : (left[0].toNumber() as Number) + (done[0].toNumber() as Number);
                        var total = k == 2 ? minutes(done[1]) : done[1].toNumber() as Number;
                        Test.assertEqualMessage(sum, total, where + ": left and done make the total");
                    }
                }
                var top = Numbers.nextIn(st, Numbers.NEXT_TOP, false)[3], left = minutes(Numbers.leftIn(st, 2, false)[0]);
                Test.assertMessage((left - top).abs() <= 1.0, "part " + p + ", state " + s + ": " + left + " left, page 31's " + top);
            }
        }
        return true;
    }

    // The titles (#202, owner 2026-12-01, Q60): DONE on pages 16 to 19, LEFT on pages 16L to 19L, page
    // 37's AHEAD style, its baseline at one height on all eight (Numbers.TITLE_BASE) on every part
    // checked, page 16 at 52 and stepped down; the title 6 % of the width clear of the edge, as drawn
    // here and, from its width here, on every screen the app builds for (280 to 466 px, a pixel's
    // leeway); below the pause band (FlowDraw.band, drawn over the pages while paused); and above
    // everything else on the page: every other text's top and every symbol's below its baseline, as
    // drawn. Logged: where the title and page 16's first digits stand on the 280, 416 and 454 px
    // screens.
    (:test)
    function titlesAtOneHeight(logger as Logger) as Boolean {
        var ps = parts(), d = NextTest.recorder();
        d.reset();
        FlowDraw.band(d);
        var band = 0.0;
        for (var i = 0; i < d.shapes.size(); i++) { if (d.shapes[i][3] > band) { band = d.shapes[i][3]; } }
        Test.assertMessage(band > 0.1, "the band drawn: " + band);
        for (var p = 0; p < ps.size(); p++) {
            Climb.use(ps[p][0] as Route, ps[p][1] as Symbol);
            Numbers.forget();
            var st = shown(states()[0]);
            for (var i = 0; i < 8; i++) {
                var left = i >= 4, page = left ? Pages.LEFT + i - 4 : 15 + i, word = left ? "LEFT" : "DONE";
                if (!PagesTest.inBuild(page)) { continue; }
                var where = "part " + p + ", page " + (16 + i % 4) + (left ? "L" : "");
                d.reset();
                Pages.drawPage(page, d, st);
                var t = d.strs.indexOf(word);
                Test.assertMessage(t >= 0 && d.strs.indexOf(left ? "DONE" : "LEFT") < 0, where + ": " + word + " in " + d.strs);
                var b = d.texts[t];
                Test.assertMessage((b[3] - Numbers.TITLE_BASE).abs() < 0.0001, where + ": the baseline at " + b[3]);
                Test.assertEqualMessage(d.cols[t], d.dimmed(Numbers.WHITE, 1.0, 0), where + ": white");
                Test.assertMessage(boxClear(d, b, Numbers.FIT_R), where + ": 6 % clear, " + b);
                var tw = b[2] - b[0], screens = [280, 360, 390, 416, 454, 466] as Array<Number>;
                for (var w = 0; w < screens.size(); w++) {
                    var px = 1.0 / screens[w];
                    var box = [0.5 - tw / 2 - px, Numbers.TITLE_BASE - Numbers.CAP * Numbers.AHEAD_TITLE - px,
                        0.5 + tw / 2 + px, Numbers.TITLE_BASE + px] as Array<Float>;
                    Test.assertMessage(Numbers.fits(box, Numbers.FIT_R), where + ": 6 % clear at " + screens[w] + " px");
                }
                Test.assertMessage(b[1] > band, where + ": the title's top " + b[1] + " under the pause band's bottom " + band);
                for (var o = 0; o < d.texts.size(); o++) {
                    if (o == t) { continue; }
                    Test.assertMessage(d.texts[o][1] > b[3], where + ": " + d.strs[o] + " under the title, " + d.texts[o]);
                }
                // The symbols, as drawn (the pages draw no other shape): each under the title.
                Test.assertMessage(d.shapes.size() > 0, where + ": a symbol drawn");
                var top = 1.0;
                for (var o = 0; o < d.shapes.size(); o++) { if (d.shapes[o][1] < top) { top = d.shapes[o][1]; } }
                Test.assertMessage(top > b[3], where + ": the highest symbol's top " + top + " under the title's baseline " + b[3]);
                if (p == 0 && (page == 15 || page == 16)) {
                    logger.debug(where + " at " + d.w + " px: the title's top " + (b[1] * d.w) + " px, the band's bottom "
                        + (band * d.w) + ", the highest symbol's top " + (top * d.w));
                }
            }
        }
        var screens = [280, 416, 454] as Array<Number>;
        for (var w = 0; w < screens.size(); w++) {
            var n = screens[w].toFloat(), f = Numbers.F52;
            var pitch = Math.round(1.4 * f * n) / n, y = 0.5 + Numbers.CAP * f / 2 - pitch;
            logger.debug("" + screens[w] + " px: the title's baseline " + (Numbers.TITLE_BASE * n) + " px, its capitals' top "
                + ((Numbers.TITLE_BASE - Numbers.CAP * Numbers.AHEAD_TITLE) * n) + ", page 16's first digits' top at 52 "
                + ((y - Numbers.CAP * f) * n));
        }
        Climb.use(RouteTest.demo(), :ferrata);
        return true;
    }

    // Pages 16 to 19 and 16L to 19L draw at every place, on every part checked (sampled's states, every
    // section's boundary among them, #217) and the route that dips below its head (a throw fails the
    // test). Ferrata's build only: Ferrata Demo's draws these pages with the same code (#217).
    (:test, :noreplay, :nodemo)
    function progressPagesDrawEverywhere(logger as Logger) as Boolean {
        var ps = parts(), d = PagesTest.draw();
        DescentTest.drawsEverywhere(DescentTest.dipRoute(), 15, 18);
        DescentTest.drawsEverywhere(DescentTest.dipRoute(), Pages.LEFT, Pages.LEFT + 3);
        for (var p = 0; p < ps.size(); p++) {
            Climb.use(ps[p][0] as Route, ps[p][1] as Symbol);
            var sts = sampled();
            for (var s = 0; s < sts.size(); s++) {
                for (var page = 15; page <= 18; page++) {
                    Pages.drawPage(page, d, shown(sts[s]));
                    Pages.drawPage(Pages.LEFT + page - 15, d, shown(sts[s]));
                }
            }
        }
        return true;
    }

    // Whether (x, y) is within r of the screen's centre (FIT_R: 6 % of the width clear of the edge;
    // 0.46: 4 % clear), to half a pixel.
    function clear(d as Draw, x as Float, y as Float, r as Float) as Boolean {
        var dx = x - 0.5, dy = y - 0.5, e = r + 0.5 / d.w;
        return dx * dx + dy * dy <= e * e;
    }

    function boxClear(d as Draw, b as Array<Float>, r as Float) as Boolean {
        return clear(d, b[0], b[1], r) && clear(d, b[2], b[1], r) && clear(d, b[0], b[3], r) && clear(d, b[2], b[3], r);
    }

    // How near the box's farthest corner comes to the edge, as a share of the width (0.06: 6 % clear).
    function margin(b as Array<Float>) as Float {
        var worst = 0.0;
        for (var i = 0; i < 4; i++) {
            var dx = b[i % 2 == 0 ? 0 : 2] - 0.5, dy = b[i < 2 ? 1 : 3] - 0.5, r = dx * dx + dy * dy;
            if (r > worst) { worst = r; }
        }
        return (0.5 - Math.sqrt(worst)).toFloat();
    }

    // Page 16 as the review of #142 first measured it: one box, the widest total's width (with the wider
    // unit) at every row's height and the top symbol's: kept to show where that overstated the corner.
    function oneBoxOf(d as Draw, st as Climb.State, f as Float) as Array<Float> {
        var font = d.semi(f), widest = 0.0;
        for (var k = 0; k < 6; k++) {
            var w = d.width(font, Numbers.rowIn(st, k % 3, k >= 3)[1]);
            if (w > widest) { widest = w; }
        }
        var ofW = d.whole(f * 0.87), gap = 0.028846, pitch = d.whole(f * 1.4), top = 0.5 + Numbers.CAP * f / 2 - pitch;
        var ftW = d.width(d.semi(Numbers.F32), "ft"), up = 0.36 * f + ofW / 2, down = ofW / 2 - 0.36 * f;
        return [0.5 - ofW / 2 - gap - widest, top - (up > Numbers.CAP * f ? up : Numbers.CAP * f),
            0.5 + ofW / 2 + gap + widest + 0.009615 + ftW, top + 2 * pitch + (down > 0 ? down : 0.0)] as Array<Float>;
    }

    // How near a row's text comes to the edge, measured here where it is drawn: its numbers from the
    // value done to the total, from the digits' top to the baseline; the unit after them from its own
    // capitals' top (CAP of 32) to the baseline.
    function rowClearance(d as Draw, st as Climb.State, f as Float, k as Number, ft as Boolean) as Float {
        var font = d.semi(f), row = Numbers.rowIn(st, k, ft), ofW = d.whole(f * 0.87), gap = 0.028846;
        var pitch = d.whole(f * 1.4), y = 0.5 + Numbers.CAP * f / 2 - pitch + k * pitch;
        var xt = 0.5 + ofW / 2 + gap + d.width(font, row[1]);
        var c = margin([0.5 - ofW / 2 - gap - d.width(font, row[0]), y - Numbers.CAP * f, xt, y] as Array<Float>);
        if (row[2].length() > 0) {
            var x1 = xt + 0.009615 + d.width(d.semi(Numbers.F32), row[2]);
            var cu = margin([xt, y - Numbers.CAP * Numbers.F32, x1, y] as Array<Float>);
            if (cu < c) { c = cu; }
        }
        return c;
    }

    // Page 16 at every place of every part, in metres and in feet: the size is the one chosen at the
    // start (each place chooses anew, the cache dropped, so it is the layout that holds, not the cache):
    // 52 with totals of four digits or fewer, in either unit (owner, 2026-11-28), on every screen
    // (#169: run it with DEVICE= each resolution, 280 to 466), and a size of the table below 52 for the
    // long ferrata's path, five digits in feet; every row keeps 4 % of the width clear of the edge, measured
    // here row by row in the font drawn. Logged per part: the nearest row with the
    // estimate under ten hours and past it, and what the one-box measure made of them.
    (:test)
    function pageSixteenFitsAndHoldsItsSize(logger as Logger) as Boolean {
        var d = PagesTest.draw(), ps = parts(), e = 0.5 / d.w;
        for (var p = 0; p < ps.size(); p++) {
            Climb.use(ps[p][0] as Route, ps[p][1] as Symbol);
            var sts = states(), where = "part " + p + ": ";
            Numbers.forget();
            var fs = Numbers.progressSize(d, shown(sts[0]));
            if (p < 2) {
                Test.assertEqualMessage(fs, Numbers.F52, where + "four-digit totals at 52");
            } else {
                Test.assertMessage(fs < Numbers.F52 && FontSizes.SEMI.indexOf(fs) >= 0, where + "a five-digit total steps down: " + fs);
            }
            // [the nearest, its state, its row, the one box's nearest], under ten hours and past it.
            var near = [[1.0, -1, "", 1.0], [1.0, -1, "", 1.0]] as Array<Array>;
            for (var s = 0; s < sts.size(); s++) {
                Numbers.forget();
                var st = shown(sts[s]), f = Numbers.progressSize(d, st), long = Numbers.longTime(st) ? 1 : 0;
                if (long == 0) { Test.assertEqualMessage(f, fs, where + "the same size at state " + s); }
                var font = d.semi(f), n = near[long], box = margin(oneBoxOf(d, st, f));
                if (box < (n[3] as Float)) { n[3] = box; }
                for (var u = 0; u < 2; u++) {
                    for (var k = 0; k < 3; k++) {
                        var row = Numbers.rowIn(st, k, u == 1);
                        Test.assertMessage(d.width(font, row[0]) <= d.width(font, row[1]), where + "done " + row[0] + " wider than its total " + row[1]);
                        var c = rowClearance(d, st, f, k, u == 1);
                        Test.assertMessage(c >= Numbers.ROWS_CLEAR - e, where + "state " + s + ", " + row[1] + " " + row[2] + " at " + f + ": " + c + " clear");
                        if (c < (n[0] as Float)) { n[0] = c; n[1] = s; n[2] = row[1] + " " + row[2]; }
                    }
                }
                Test.assertMessage(Numbers.progressClearance(d, st, f) >= Numbers.ROWS_CLEAR - e, where + "state " + s + ": the symbols too");
            }
            for (var l = 0; l < 2; l++) {
                var n = near[l];
                if ((n[1] as Number) < 0) { continue; }
                var at = n[1] as Number, size = l == 0 ? fs : Numbers.progressSize(d, shown(sts[at]));
                var line = where + (l == 0 ? "under ten hours" : "past ten hours") + ": size " + size.toString()
                    + ", nearest row " + (n[2] as String) + " at state " + at.toString() + ", " + (n[0] as Float).toString()
                    + " of the width clear; the one box said " + (n[3] as Float).toString();
                logger.debug(line);
            }
        }
        return true;
    }

    // Pages 17 to 19 at every place of every part, in metres and in feet: chosen afresh each time, the
    // right edge and the two lines stay where they were at the start (only the symbol moves), the value
    // done sits after its symbol, and the group stays 6 % clear of the edge, from the symbol or "of" at
    // the left to the second baseline.
    (:premium, :test)
    function pagesSeventeenToNineteenStayPut(logger as Logger) as Boolean {
        var d = PagesTest.draw(), ps = parts();
        for (var p = 0; p < ps.size(); p++) {
            Climb.use(ps[p][0] as Route, ps[p][1] as Symbol);
            var sts = states();
            for (var u = 0; u < 2; u++) {
                for (var k = 0; k < 3; k++) {
                    var ft = u == 1, where = "part " + p + ", page " + (17 + k) + (ft ? " in feet: " : ": ");
                    Numbers.forget();
                    var f = Numbers.oneFitted(d, shown(sts[0]), k)[6], first = Numbers.oneLayout(d, Numbers.rowIn(sts[0], k, ft), f);
                    var moves = 0, x = first[1];
                    for (var s = 0; s < sts.size(); s++) {
                        Numbers.forget();
                        var size = Numbers.oneFitted(d, shown(sts[s]), k)[6], row = Numbers.rowIn(sts[s], k, ft);
                        var L = Numbers.oneLayout(d, row, size);
                        if (!Numbers.longTime(sts[s]) || k < 2) {
                            Test.assertEqualMessage(size, f, where + "the size at state " + s);
                            Test.assertEqualMessage(L[0], first[0], where + "the right edge at state " + s);
                            Test.assertEqualMessage(L[2], first[2], where + "the first line at state " + s);
                            Test.assertEqualMessage(L[3], first[3], where + "the second line at state " + s);
                        }
                        if (L[1] != x) { moves++; x = L[1]; }
                        var textLeft = L[0] - L[5] - d.width(d.semi(L[6]), row[0]);
                        Test.assertMessage(textLeft >= L[1] + L[4] / 2, where + "the value over its symbol at state " + s);
                        var ofLeft = L[0] - L[5] - d.width(d.semi(L[7]), row[1]) - d.width(d.semi(Numbers.F40), "of ");
                        var x0 = L[1] - L[4] / 2 < ofLeft ? L[1] - L[4] / 2 : ofLeft;
                        var b = [x0, L[2] - Numbers.CAP * L[6], L[0], L[3]] as Array<Float>;
                        Test.assertMessage(boxClear(d, b, Numbers.FIT_R), where + "state " + s + " at " + L[6] + ": " + b + " not clear of the edge");
                    }
                    logger.debug(where + "size " + f + ", the symbol moved " + moves + " times");
                }
            }
        }
        return true;
    }

    // Memory (review of #142): every page drawn in turn on the Daubenhorn, the parked ones too, each at
    // the start, halfway and the top, the memory in use logged after each. The fonts stay loaded once
    // drawn, so the most is the peak the pages reach.
    (:test, :noreplay)
    function memoryAfterEveryPage(logger as Logger) as Boolean {
        Climb.use(PagesTest.daubenhorn(false), :ferrata);
        var d = PagesTest.draw(), total = Climb.totalD().toFloat(), peak = 0;
        var sts = [at(0.0, 0.0, 1.0), at(total / 2, 60.0, 1.0), at(total, 140.0, 1.0)] as Array<Climb.State>;
        for (var page = 0; page <= Pages.LEFT + 3; page++) {
            if (page > 20 && page < Pages.LEFT) { continue; }
            for (var s = 0; s < sts.size(); s++) { Pages.drawPage(page, d, shown(sts[s])); }
            var used = System.getSystemStats().usedMemory;
            if (used > peak) { peak = used; }
            logger.debug("page " + (page >= Pages.LEFT ? (page - Pages.LEFT + 16).toString() + "L" : (page + 1).toString()) + ": " + used + " bytes in use");
        }
        logger.debug("peak " + peak + " of " + System.getSystemStats().totalMemory + " bytes, at "
            + System.getDeviceSettings().screenWidth + " px");
        return true;
    }
}
