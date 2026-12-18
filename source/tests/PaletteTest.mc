using Toybox.Graphics;
using Toybox.WatchUi;

import Toybox.Lang;
import Toybox.Test;

// The MIP palette (#39, resources-mip/palette): on a 64-colour screen the grades are the owner's
// ladder, every colour the code names draws in the four levels a channel, a dim is a level down and
// never black, and page 20's three row tones read apart. Every test but the first hands Palette the
// MIP palette, so they hold on any screen, and puts the build's own back after.
module PaletteTest {

    // resources-mip/palette/palette.json, as Palette.use takes it (tools/tests/test_mip_palette.py
    // holds the file to the owner's values, and this to the file).
    function mip() as Dictionary {
        return {
            "grades" => ["AAAAAA", "AAFFFF", "AAFFAA", "FFFF00", "FFAA55", "FFAA00", "FF5555", "FF5500", "FF0055",
                "FF0000", "FF0000", "FF0000", "FF0000"],
            "colours" => {"c8d0d0" => "AAAAAA", "99aaaa" => "AAAAAA", "9aa0a3" => "AAAAAA", "9aa3ad" => "AAAAAA", "7f8a8a" => "555555",
                "777777" => "555555", "666666" => "555555", "4a5050" => "555555", "444444" => "555555",
                "333333" => "555555", "ff6f3c" => "FF5500", "3a86ff" => "0055FF", "3fd77f" => "55FF55",
                "ff4b4b" => "FF0000", "ffd60a" => "FFFF00", "8ecae6" => "AAFFFF",
                "ff8c1a" => "FFAA00", "ff8a50" => "FFAA55", "1f2426" => "000000", "3a4245" => "555555",
                "7d8a8e" => "AAAAAA", "c24e22" => "AA5500"}
        } as Dictionary;
    }

    function restore() as Void {
        Palette.use(WatchUi.loadResource(Rez.JsonData.palette) as Dictionary);
    }

    // Whether every channel of c is one of the four levels.
    function onLevels(c as Number) as Boolean {
        for (var sh = 0; sh <= 16; sh += 8) {
            if (((c >> sh) & 0xff) % 0x55 != 0) { return false; }
        }
        return (c >> 24) == 0;
    }

    // The build's palette: a MIP build's grades are the owner's, any other build's the heat scale.
    (:test)
    function theBuildsPaletteIsItsScreens(logger as Logger) as Boolean {
        restore();
        var t = Palette.halfSteps(), want = mip()["grades"] as Array<String>;
        Test.assertEqualMessage(t.size(), 13, "walking and twelve half steps");
        if (Palette.mip) {
            for (var g = 0; g < 13; g++) { Test.assertEqualMessage(t[g], want[g].toNumberWithBase(16), "MIP grade " + g); }
        } else {
            Test.assertEqualMessage(t[1], Palette.HEAT_AMBER[1], "grade A from the heat scale");
            Test.assertEqualMessage(Palette.colours.size(), 0, "no colour remapped");
        }
        return true;
    }

    // On MIP: the owner's ladder, W to E each its own colour, E to F/G red.
    (:test)
    function mipGradesAreTheLadder(logger as Logger) as Boolean {
        Palette.use(mip());
        var t = Palette.halfSteps();
        restore();
        for (var g = 0; g < 13; g++) {
            Test.assertMessage(onLevels(t[g]), "grade " + g + " on the four levels");
            if (g >= 1 && g <= 9) { Test.assertMessage(t[g] != t[g - 1], "grade " + g + " apart from " + (g - 1)); }
        }
        Test.assertEqualMessage(t[0], 0xaaaaaa, "W grey, not violet");
        Test.assertEqualMessage(t[12], 0xff0000, "F/G as E");
        return true;
    }

    // On MIP every colour drawn is on the four levels: the code's named colours by the palette, any
    // other at the nearest level, and the greys stay grey.
    (:test)
    function mipColoursAreOnTheLevels(logger as Logger) as Boolean {
        var d = PagesTest.draw();
        Palette.use(mip());
        var named = [Widgets.CLIMBER, Widgets.REST, Widgets.GREEN, Widgets.RED, Widgets.WARNING, Widgets.SCALE,
            Widgets.WHITE, Numbers.GREY, Numbers.TOTAL_GREY, Pages.DIM, Flow.WHITE, Flow.GREY, Flow.DIM, Flow.SYNC,
            Symbols.PATH, d.MUTED, 0x666666, 0x444444, 0x333333, 0x123456] as Array<Number>;
        var of = [] as Array<Number>;
        for (var i = 0; i < named.size(); i++) { of.add(Palette.of(named[i])); }
        var grades = Palette.halfSteps();
        restore();
        for (var i = 0; i < named.size(); i++) {
            Test.assertMessage(onLevels(of[i]), named[i].format("%06x") + " to " + of[i].format("%06x"));
        }
        Test.assertEqualMessage(of[8], 0xaaaaaa, "the total grey grey, not violet");
        Test.assertEqualMessage(of[9], 0x555555, "Pages.DIM grey, not teal");
        Test.assertEqualMessage(of[13], grades[1], "sync is grade A");
        Test.assertEqualMessage(of[4], 0xffff00, "warning yellow");
        Test.assertEqualMessage(of[19], 0x005555, "an unnamed colour at the nearest levels");
        return true;
    }

    // On MIP Draw.ink draws the palette's colour for a named one, and the rest as they are (the screen
    // takes the nearest); off MIP it draws every colour as named. fillOf holds the colour ink drew.
    (:test)
    function inkDrawsThePalettes(logger as Logger) as Boolean {
        var d = PagesTest.draw();
        if (!(d.dc has :setFill) || !(Graphics has :createColor)) { return true; }
        Palette.use(mip());
        d.ink(Widgets.CLIMBER);
        var climber = d.fillOf;
        d.ink(Pages.DIM);
        var dim = d.fillOf;
        d.ink(0xaa5500);
        var level = d.fillOf;
        Palette.use({} as Dictionary);
        d.ink(Widgets.CLIMBER);
        var amoled = d.fillOf;
        restore();
        Test.assertEqualMessage(climber, 0xff5500, "the climber's MIP colour");
        Test.assertEqualMessage(dim, 0x555555, "Pages.DIM grey, not teal");
        Test.assertEqualMessage(level, 0xaa5500, "a MIP colour as it is");
        Test.assertEqualMessage(amoled, Widgets.CLIMBER, "off MIP, as named");
        return true;
    }

    // On MIP a dim is one level down a channel, for both of the pages' factors, and never black.
    (:test)
    function mipDimIsALevelDown(logger as Logger) as Boolean {
        var d = PagesTest.draw();
        Palette.use(mip());
        var a = d.darken(0xffaa55, 0.33), b = d.darken(0xffaa55, Widgets.COL_DIM), grey = d.darken(Pages.DIM, 0.33);
        var w = d.grade(0, true), full = d.darken(Widgets.CLIMBER, 1.0);
        restore();
        Test.assertEqualMessage(a, 0xaa5500, "0.33 one level down");
        Test.assertEqualMessage(b, 0xaa5500, "0.55 one level down");
        Test.assertEqualMessage(grey, 0x555555, "the darkest grey stays on the screen");
        Test.assertEqualMessage(w, 0x555555, "climbed walking");
        Test.assertEqualMessage(full, 0xff5500, "at full, the climber's MIP colour");
        Test.assertEqualMessage(Palette.down(0xaaaaaa, 2), 0x555555, "two levels down stop before black");
        return true;
    }

    // Draw.climbed (#181): on MIP one grey for every grade, apart from every grade's colour and the
    // labels' grey, and not black; off MIP each grade dimmed, as before. It holds the colour, not that
    // the pages draw with it.
    (:test)
    function mipClimbedIsOneGrey(logger as Logger) as Boolean {
        var d = PagesTest.draw();
        Palette.use(mip());
        var climbed = [] as Array<Number>, ahead = [] as Array<Number>, label = Palette.of(d.MUTED);
        for (var g = 0; g < 13; g++) { climbed.add(d.climbed(g)); ahead.add(d.grade(g, false)); }
        Palette.use({} as Dictionary);
        var off = [] as Array<Number>, dimmed = [] as Array<Number>;
        for (var g = 0; g < 13; g++) { off.add(d.climbed(g)); dimmed.add(d.darken(Palette.halfSteps()[g], 0.33)); }
        restore();
        for (var g = 0; g < 13; g++) {
            Test.assertEqualMessage(climbed[g], 0x555555, "grade " + g + " climbed in the grey");
            for (var k = 0; k < 13; k++) { Test.assertMessage(climbed[g] != ahead[k], "the grey apart from grade " + k); }
            Test.assertEqualMessage(off[g], dimmed[g], "off MIP, grade " + g + " dimmed as before");
            Test.assertMessage(off[g] != 0x555555, "off MIP, grade " + g + " not the grey");
        }
        Test.assertMessage(climbed[0] != label, "the grey apart from the labels'");
        Test.assertMessage(climbed[0] != 0, "the grey not black");
        return true;
    }

    // Page 20 on MIP (#68): the current row brightest, the others a level down, the rows at 0:00 two:
    // the times (white) three apart, and every grade's current row apart from its others. A dim never
    // goes to black, so W's name (AAAAAA) and the grey "in" have one level below them: 555555 on the
    // others and on the rows at 0:00 alike, the times alone telling those apart. Every other grade's
    // name reads three apart.
    (:premium, :test)
    function mipPage20Tones(logger as Logger) as Boolean {
        var d = PagesTest.draw();
        Palette.use(mip());
        var white = [] as Array<Number>, cur = [] as Array<Number>, past = [] as Array<Number>, zero = [] as Array<Number>;
        for (var k = 0; k < 3; k++) { white.add(d.dimmed(Numbers.WHITE, Numbers.GRADE_TONE[k], k)); }
        for (var g = 0; g < 13; g++) {
            cur.add(d.dimmed(d.grade(g, false), 1.0, Numbers.gradeTone(true, 0.0)));
            past.add(d.dimmed(d.grade(g, false), 0.85, Numbers.gradeTone(false, 60.0)));
            zero.add(d.dimmed(d.grade(g, false), 0.4, Numbers.gradeTone(false, 0.0)));
        }
        var greyPast = d.dimmed(Numbers.GREY, 0.85, Numbers.gradeTone(false, 60.0));
        var greyZero = d.dimmed(Numbers.GREY, 0.4, Numbers.gradeTone(false, 0.0));
        restore();
        Test.assertEqualMessage(white[0], 0xffffff, "the current time white");
        Test.assertEqualMessage(white[1], 0xaaaaaa, "another time a level down");
        Test.assertEqualMessage(white[2], 0x555555, "a time at 0:00 two");
        for (var g = 0; g < 13; g++) {
            Test.assertMessage(cur[g] != past[g], "grade " + g + ": current and other apart");
            if (g > 0) { Test.assertMessage(past[g] != zero[g], "grade " + g + ": other and 0:00 apart"); }
        }
        Test.assertEqualMessage(past[0], 0x555555, "W's name on another row");
        Test.assertEqualMessage(zero[0], 0x555555, "W's name at 0:00 the same, never black");
        Test.assertEqualMessage(greyPast, 0x555555, "\"in\" on another row");
        Test.assertEqualMessage(greyZero, 0x555555, "\"in\" at 0:00 the same, never black");
        return true;
    }

    // On AMOLED (the palette resource empty) page 20 keeps the mock's brightness.
    (:premium, :test)
    function page20TonesOffMipAreTheMocks(logger as Logger) as Boolean {
        var d = PagesTest.draw();
        Palette.use({} as Dictionary);
        var past = d.dimmed(0xffffff, Numbers.GRADE_TONE[1], 1), zero = d.dimmed(0xffffff, Numbers.GRADE_TONE[2], 2);
        var cur = d.dimmed(0xffffff, Numbers.GRADE_TONE[0], 0);
        restore();
        Test.assertEqualMessage(cur, 0xffffff, "the current at full");
        Test.assertEqualMessage(past, 0xd8d8d8, "the others at 0.85");
        Test.assertEqualMessage(zero, 0x666666, "0:00 at 0.4");
        return true;
    }
}
